import React, { useState, useEffect } from 'react';
import { useParams, useNavigate, Link } from 'react-router-dom';
import { motion } from 'framer-motion';
import { 
  Star, Clock, MapPin, Phone, Award, Calendar, ChevronLeft,
  Languages, CheckCircle, Loader2, ArrowRight, FileText, Image as ImageIcon
} from 'lucide-react';
import api from '../lib/api';
import { useAuth } from '../contexts/AuthContext';
import { Toaster, toast } from 'sonner';
import { useTranslation } from 'react-i18next';
import { useAutoTranslate } from '../hooks/useAutoTranslate';
import AddressAutocomplete from '../components/AddressAutocomplete';
import SmartPayment from '../components/PaymentComponents';
import SlotPicker from '../components/Booking/SlotPicker';

export function PriestsListPage() {
  const [priests, setPriests] = useState([]);
  const [loading, setLoading] = useState(true);
  const [filters, setFilters] = useState({
    specialization: '',
    language: ''
  });
  const { t } = useTranslation();

  useEffect(() => {
    fetchPriests();
  }, [filters]);

  const fetchPriests = async () => {
    try {
      const params = new URLSearchParams();
      if (filters.specialization) params.append('specialization', filters.specialization);
      if (filters.language) params.append('language', filters.language);
      
      const res = await api.get(`/api/priests?${params.toString()}`);
      setPriests(res.data.priests || []);
    } catch (error) {
      console.error('Error fetching priests:', error);
    } finally {
      setLoading(false);
    }
  };

  return (
    <div className="min-h-screen pt-20 pb-24 md:pb-12 bg-gradient-to-b from-cream to-parchment">
      <div className="max-w-7xl mx-auto px-4 py-8">
        <motion.div 
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          className="mb-8"
        >
          <h1 className="font-cinzel text-3xl md:text-4xl font-bold text-maroon mb-2">
            {t('priest.title')}
          </h1>
          <p className="text-gray-600">
            {t('landing.features.priests.desc')}
          </p>
        </motion.div>

        {/* Filters */}
        <div className="card p-4 mb-8">
          <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">{t('priest.filters.specialization')}</label>
              <select
                value={filters.specialization}
                onChange={(e) => setFilters({ ...filters, specialization: e.target.value })}
                className="input-field"
                data-testid="filter-specialization"
              >
                <option value="">{t('common.all')} {t('priest.filters.specialization')}</option>
                <option value="Vedic Rituals">Vedic Rituals</option>
                <option value="Satyanarayana">Satyanarayana Pooja</option>
                <option value="Griha Pravesh">Griha Pravesh</option>
                <option value="Homam">Homam</option>
                <option value="Navagraha">Navagraha Pooja</option>
              </select>
            </div>
            <div>
              <label className="block text-sm font-medium text-gray-700 mb-2">{t('priest.filters.language')}</label>
              <select
                value={filters.language}
                onChange={(e) => setFilters({ ...filters, language: e.target.value })}
                className="input-field"
                data-testid="filter-language"
              >
                <option value="">{t('common.all')} {t('priest.filters.language')}</option>
                <option value="Hindi">Hindi</option>
                <option value="Sanskrit">Sanskrit</option>
                <option value="Tamil">Tamil</option>
                <option value="Telugu">Telugu</option>
                <option value="English">English</option>
              </select>
            </div>
          </div>
        </div>

        {/* Priests Grid */}
        {loading ? (
          <div className="flex items-center justify-center py-20">
            <Loader2 className="w-8 h-8 text-saffron animate-spin" />
          </div>
        ) : (
          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-6">
            {priests.map((priest, index) => (
              <motion.div 
                key={priest.id}
                className="card p-6"
                initial={{ opacity: 0, y: 20 }}
                animate={{ opacity: 1, y: 0 }}
                transition={{ delay: index * 0.1 }}
              >
                <div className="flex items-start gap-4 mb-4">
                  <div className="w-16 h-16 bg-gradient-to-br from-saffron-light via-saffron to-sindoor rounded-full flex items-center justify-center text-white text-2xl font-cinzel flex-shrink-0">
                    {priest.user_name?.charAt(0)}
                  </div>
                  <div className="flex-1 min-w-0">
                    <h3 className="font-cinzel font-semibold text-maroon truncate">{priest.user_name}</h3>
                    <div className="flex items-center gap-1 text-sm text-gray-600">
                      <Star className="w-4 h-4 text-gold fill-gold" />
                      <span>{priest.rating}</span>
                      <span className="text-gray-400">({priest.total_reviews} reviews)</span>
                    </div>
                  </div>
                  {priest.is_verified && (
                    <span className="bg-green-100 text-green-700 text-xs px-2 py-1 rounded-full flex items-center gap-1 flex-shrink-0">
                      <Award className="w-3 h-3" /> Verified
                    </span>
                  )}
                </div>
                
                <p className="text-gray-600 text-sm mb-4 line-clamp-2">{priest.bio}</p>
                
                <div className="flex flex-wrap gap-2 mb-4">
                  {priest.specializations?.slice(0, 3).map((spec, i) => (
                    <span key={i} className="bg-orange-50 text-saffron-dark text-xs px-2 py-1 rounded-full">
                      {spec}
                    </span>
                  ))}
                </div>
                
                <div className="flex items-center justify-between text-sm text-gray-600 mb-4">
                  <span className="flex items-center gap-1">
                    <Clock className="w-4 h-4" />
                    {priest.experience_years} years
                  </span>
                  <span className="flex items-center gap-1">
                    <Languages className="w-4 h-4" />
                    {priest.languages?.slice(0, 2).join(', ')}
                  </span>
                </div>
                
                <Link 
                  to={`/priests/${priest.id}`} 
                  className="btn-primary w-full text-center block"
                  data-testid={`view-priest-${priest.id}`}
                >
                  {t('priest.card.viewProfile')}
                </Link>
              </motion.div>
            ))}
          </div>
        )}

        {!loading && priests.length === 0 && (
          <div className="text-center py-20">
            <p className="text-gray-500 mb-4">{t('common.noResults')}</p>
            <button 
              onClick={() => setFilters({ specialization: '', language: '' })}
              className="btn-secondary"
            >
              {t('common.tryAgain')}
            </button>
          </div>
        )}
      </div>
    </div>
  );
}

export function PriestDetailPage() {
  const { id } = useParams();
  const navigate = useNavigate();
  const { user } = useAuth();
  const { t } = useTranslation();
  const [priest, setPriest] = useState(null);
  const [loading, setLoading] = useState(true);
  const [selectedService, setSelectedService] = useState(null);
  const [bookingDate, setBookingDate] = useState('');
  const [slotStart, setSlotStart] = useState('');
  const [slotEnd, setSlotEnd] = useState('');
  const [bookingType, setBookingType] = useState('online');
  const [address, setAddress] = useState('');
  const [notes, setNotes] = useState('');
  const [bookingLoading, setBookingLoading] = useState(false);

  useEffect(() => {
    fetchPriest();
  }, [id]);

  const fetchPriest = async () => {
    try {
      const res = await api.get(`/api/priests/${id}`);
      setPriest(res.data);
    } catch (error) {
      console.error('Error fetching priest:', error);
      toast.error('Priest not found');
      navigate('/priests');
    } finally {
      setLoading(false);
    }
  };

  const [paymentModal, setPaymentModal] = useState(null);

  const handleBooking = async () => {
    if (!user) {
      toast.error('Please login to book');
      navigate('/login');
      return;
    }
    if (!selectedService || !bookingDate) {
      toast.error('Please select a service and time slot');
      return;
    }
    if (bookingType === 'home_visit' && !address) {
      toast.error('Please provide your address for home visit');
      return;
    }

    setBookingLoading(true);
    try {
      const res = await api.post('/api/bookings', {
        priest_id: id,
        service_name: selectedService.name,
        booking_date: bookingDate,
        booking_type: bookingType,
        slot_start: slotStart || null,
        slot_end: slotEnd || null,
        address: bookingType === 'home_visit' ? address : null,
        notes
      });
      
      if (res.data.requires_payment) {
        setPaymentModal({
          bookingId: res.data.booking_id,
          serviceName: selectedService.name,
          price: res.data.price,
          priceBreakdown: res.data.price_breakdown,
          totalAmount: res.data.price_breakdown?.total || res.data.price,
          razorpayOrderId: res.data.razorpay_order_id,
          razorpayKey: res.data.razorpay_key,
        });
      } else {
        toast.success('Booking created successfully!');
        navigate('/dashboard');
      }
    } catch (error) {
      toast.error(error.response?.data?.detail || 'Booking failed');
    } finally {
      setBookingLoading(false);
    }
  };

  const handlePaymentSuccess = async (paymentData) => {
    try {
      const res = await api.post(`/api/bookings/${paymentModal.bookingId}/confirm-payment`, {
        payment_id: paymentData.payment_id,
      });
      toast.success('Payment successful! Booking confirmed. You can now chat with your priest in Messages.');
      setPaymentModal(null);
      navigate('/dashboard');
    } catch (error) {
      toast.error(error.response?.data?.detail || 'Payment confirmation failed');
    }
  };

  if (loading) {
    return (
      <div className="min-h-screen pt-20 flex items-center justify-center">
        <Loader2 className="w-8 h-8 text-saffron animate-spin" />
      </div>
    );
  }

  if (!priest) return null;

  return (
    <div className="min-h-screen pt-20 pb-24 md:pb-12 bg-gradient-to-b from-cream to-parchment">
      <Toaster position="top-center" richColors />
      <div className="max-w-7xl mx-auto px-4 py-8">
        <button 
          onClick={() => navigate('/priests')}
          className="flex items-center gap-2 text-gray-600 hover:text-maroon mb-6"
          data-testid="back-to-priests"
        >
          <ChevronLeft className="w-5 h-5" />
          {t('common.back')}
        </button>

        <div className="grid grid-cols-1 lg:grid-cols-3 gap-8">
          {/* Priest Info */}
          <div className="lg:col-span-2 space-y-6">
            <motion.div 
              className="card p-6"
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
            >
              <div className="flex items-start gap-6">
                <div className="w-24 h-24 bg-gradient-to-br from-saffron-light via-saffron to-sindoor rounded-full flex items-center justify-center text-white text-4xl font-cinzel flex-shrink-0">
                  {priest.user_name?.charAt(0)}
                </div>
                <div className="flex-1">
                  <div className="flex items-center gap-3 mb-2">
                    <h1 className="font-cinzel text-2xl font-bold text-maroon">{priest.user_name}</h1>
                    {priest.is_verified && (
                      <span className="bg-green-100 text-green-700 text-sm px-3 py-1 rounded-full flex items-center gap-1">
                        <CheckCircle className="w-4 h-4" /> Verified
                      </span>
                    )}
                  </div>
                  <div className="flex items-center gap-4 text-sm text-gray-600 mb-4">
                    <span className="flex items-center gap-1">
                      <Star className="w-4 h-4 text-gold fill-gold" />
                      {priest.rating} ({priest.total_reviews} reviews)
                    </span>
                    <span className="flex items-center gap-1">
                      <Clock className="w-4 h-4" />
                      {priest.experience_years} years experience
                    </span>
                  </div>
                  <p className="text-gray-600">{priest.bio}</p>
                </div>
              </div>

              <div className="mt-6 pt-6 border-t border-orange-100">
                <div className="grid grid-cols-2 gap-4">
                  <div>
                    <h4 className="font-medium text-gray-700 mb-2">Specializations</h4>
                    <div className="flex flex-wrap gap-2">
                      {priest.specializations?.map((spec, i) => (
                        <span key={i} className="bg-orange-50 text-saffron-dark text-sm px-3 py-1 rounded-full">
                          {spec}
                        </span>
                      ))}
                    </div>
                  </div>
                  <div>
                    <h4 className="font-medium text-gray-700 mb-2">Languages</h4>
                    <div className="flex flex-wrap gap-2">
                      {priest.languages?.map((lang, i) => (
                        <span key={i} className="bg-gray-100 text-gray-700 text-sm px-3 py-1 rounded-full">
                          {lang}
                        </span>
                      ))}
                    </div>
                  </div>
                </div>
              </div>
            </motion.div>

            {/* Services */}
            <motion.div 
              className="card p-6"
              initial={{ opacity: 0, y: 20 }}
              animate={{ opacity: 1, y: 0 }}
              transition={{ delay: 0.1 }}
            >
              <h2 className="font-cinzel text-xl font-bold text-maroon mb-4">{t('priest.profile.services')}</h2>
              <div className="space-y-4">
                {priest.services?.map((service, index) => (
                  <div 
                    key={index}
                    onClick={() => setSelectedService(service)}
                    className={`p-4 rounded-xl border-2 cursor-pointer transition-all ${
                      selectedService?.name === service.name 
                        ? 'border-saffron bg-orange-50' 
                        : 'border-gray-100 hover:border-orange-200'
                    }`}
                    data-testid={`service-${index}`}
                  >
                    <div className="flex items-center justify-between mb-2">
                      <h3 className="font-semibold text-gray-800">{service.name}</h3>
                      <span className="text-saffron font-bold text-lg">₹{service.price}</span>
                    </div>
                    <p className="text-gray-600 text-sm mb-2">{service.description}</p>
                    <div className="flex items-center gap-4 text-sm text-gray-500">
                      <span className="flex items-center gap-1">
                        <Clock className="w-4 h-4" />
                        {service.duration_minutes} mins
                      </span>
                      <span className="bg-gray-100 px-2 py-0.5 rounded-full text-xs">
                        {service.category}
                      </span>
                    </div>

                    {/* Samagri List - show when selected */}
                    {selectedService?.name === service.name && (service.samagri_list?.length > 0 || service.samagri_pdf_url || service.samagri_image_url) && (
                      <div className="mt-3 pt-3 border-t border-orange-200">
                        <p className="text-sm font-semibold text-maroon mb-2">Items needed for this puja:</p>

                        {(service.samagri_pdf_url || service.samagri_image_url) && (
                          <div className="flex gap-2 mb-2">
                            {service.samagri_pdf_url && (
                              <a href={service.samagri_pdf_url} target="_blank" rel="noopener noreferrer"
                                className="flex items-center gap-1 bg-red-50 text-red-600 px-3 py-1.5 rounded-lg text-xs font-medium hover:bg-red-100">
                                <FileText className="w-3 h-3" /> View Samagri PDF
                              </a>
                            )}
                            {service.samagri_image_url && (
                              <a href={service.samagri_image_url} target="_blank" rel="noopener noreferrer"
                                className="flex items-center gap-1 bg-blue-50 text-blue-600 px-3 py-1.5 rounded-lg text-xs font-medium hover:bg-blue-100">
                                <ImageIcon className="w-3 h-3" /> View Photo
                              </a>
                            )}
                          </div>
                        )}

                        {service.samagri_list?.length > 0 && (
                          <div className="grid grid-cols-2 gap-1.5">
                            {service.samagri_list.map((item, idx) => (
                              <div key={idx} className="flex items-center gap-2 text-sm">
                                <span className="w-1.5 h-1.5 rounded-full bg-saffron flex-shrink-0" />
                                <span className="text-gray-700">{item.name}</span>
                                {item.quantity && <span className="text-gray-400 text-xs">({item.quantity})</span>}
                                {item.optional && <span className="text-blue-400 text-xs italic">optional</span>}
                              </div>
                            ))}
                          </div>
                        )}
                      </div>
                    )}
                  </div>
                ))}
              </div>
            </motion.div>
          </div>

          {/* Booking Form */}
          <div className="lg:col-span-1">
            <motion.div 
              className="card p-6 sticky top-24"
              initial={{ opacity: 0, x: 20 }}
              animate={{ opacity: 1, x: 0 }}
            >
              <h2 className="font-cinzel text-xl font-bold text-maroon mb-4">{t('priest.booking.selectService')}</h2>
              
              {selectedService ? (
                <div className="bg-orange-50 p-4 rounded-xl mb-4">
                  <p className="text-sm text-gray-600">Selected Service</p>
                  <p className="font-semibold text-maroon">{selectedService.name}</p>
                  <p className="text-saffron font-bold">₹{selectedService.price}</p>
                </div>
              ) : (
                <p className="text-gray-500 text-sm mb-4">{t('priest.booking.selectService')}</p>
              )}

              <div className="space-y-4">
                <SlotPicker
                  priestId={id}
                  onSelectSlot={(slotData) => {
                    setBookingDate(slotData.datetime);
                    setSlotStart(slotData.slot_start);
                    setSlotEnd(slotData.slot_end);
                  }}
                />

                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-2">{t('booking.details.location')}</label>
                  <select
                    value={bookingType}
                    onChange={(e) => setBookingType(e.target.value)}
                    className="input-field"
                    data-testid="booking-type"
                  >
                    <option value="online">{t('classes.locationType.online')}</option>
                    <option value="home_visit">{t('classes.locationType.homeVisit')}</option>
                  </select>
                </div>

                {bookingType === 'home_visit' && (
                  <div>
                    <AddressAutocomplete
                      label="Address"
                      value={address}
                      onChange={(value) => setAddress(value)}
                      onSelect={(placeDetails) => {
                        setAddress(placeDetails.formatted_address || placeDetails.address || address);
                      }}
                      placeholder="Search for your address..."
                      testId="booking-address"
                    />
                  </div>
                )}

                <div>
                  <label className="block text-sm font-medium text-gray-700 mb-2">Special Notes (Optional)</label>
                  <textarea
                    value={notes}
                    onChange={(e) => setNotes(e.target.value)}
                    className="input-field"
                    rows={2}
                    placeholder="Any specific requirements..."
                    data-testid="booking-notes"
                  />
                </div>

                <button
                  onClick={handleBooking}
                  disabled={!selectedService || !bookingDate || bookingLoading}
                  className="btn-primary w-full flex items-center justify-center gap-2"
                  data-testid="confirm-booking"
                >
                  {bookingLoading ? (
                    <Loader2 className="w-5 h-5 animate-spin" />
                  ) : (
                    <>
                      {t('priest.booking.confirmBooking')} <ArrowRight className="w-5 h-5" />
                    </>
                  )}
                </button>
              </div>
            </motion.div>
          </div>
        </div>
      </div>

      {/* Payment Modal */}
      {paymentModal && (
        <div className="fixed inset-0 bg-black/50 z-50 flex items-center justify-center p-4" onClick={() => setPaymentModal(null)}>
          <div className="bg-white rounded-2xl p-6 w-full max-w-md shadow-2xl max-h-[90vh] overflow-y-auto" onClick={e => e.stopPropagation()} data-testid="booking-payment-modal">
            <h3 className="font-cinzel text-lg font-semibold text-gray-800 mb-1">Complete Payment</h3>
            <p className="text-sm text-gray-500 mb-4">{paymentModal.serviceName}</p>
            
            {paymentModal.priceBreakdown && (
              <div className="bg-orange-50 rounded-xl p-4 mb-4 space-y-2 text-sm">
                <div className="flex justify-between"><span className="text-gray-600">Service Fee</span><span className="font-medium">₹{paymentModal.priceBreakdown.base_price}</span></div>
                {paymentModal.priceBreakdown.platform_fee > 0 && (
                  <div className="flex justify-between"><span className="text-gray-600">Platform Fee ({paymentModal.priceBreakdown.platform_fee_percent}%)</span><span>₹{paymentModal.priceBreakdown.platform_fee}</span></div>
                )}
                {paymentModal.priceBreakdown.gst > 0 && (
                  <div className="flex justify-between"><span className="text-gray-600">{paymentModal.priceBreakdown.tax_label} ({paymentModal.priceBreakdown.gst_percent}%)</span><span>₹{paymentModal.priceBreakdown.gst.toFixed(2)}</span></div>
                )}
                <div className="flex justify-between pt-2 border-t border-orange-200 font-bold"><span>Total</span><span className="text-lg text-maroon">₹{paymentModal.totalAmount?.toFixed(2)}</span></div>
              </div>
            )}

            <SmartPayment
              amount={paymentModal.totalAmount}
              onSuccess={handlePaymentSuccess}
              onError={(err) => toast.error(err)}
              description={`Puja Booking: ${paymentModal.serviceName}`}
              metadata={{ type: 'puja_booking', booking_id: paymentModal.bookingId }}
              razorpayOrderId={paymentModal.razorpayOrderId}
              razorpayKey={paymentModal.razorpayKey}
            />
          </div>
        </div>
      )}
    </div>
  );
}
